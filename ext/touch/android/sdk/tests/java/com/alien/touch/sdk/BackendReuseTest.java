package com.alien.touch.sdk;

import android.animation.ObjectAnimator;
import android.animation.StateListAnimator;
import android.app.Activity;
import android.app.Instrumentation;
import android.content.Context;
import android.content.res.Configuration;
import android.graphics.Color;
import android.graphics.Typeface;
import android.os.Bundle;
import android.os.SystemClock;
import android.util.Log;
import android.view.MotionEvent;
import android.view.View;
import android.view.ViewOutlineProvider;
import android.widget.FrameLayout;
import android.widget.ImageView;
import android.widget.TextView;

import com.alien.touch.AlienGestureClassifier;
import com.alien.touch.AlienViewBackend.MeasuredSize;
import com.alien.touch.AmProtocol;

/** Exercises recycling against Android's real View, RenderNode and TextView implementations. */
public final class BackendReuseTest extends Instrumentation {
    private AndroidViewBackend backend;
    private View reused;
    private int taps;
    private int longPresses;

    @Override
    public void onCreate(Bundle arguments) {
        super.onCreate(arguments);
        start();
    }

    @Override
    public void onStart() {
        Bundle result = new Bundle();
        runOnMainSync(() -> {
            try {
                Context context = getTargetContext();
                backend = new AndroidViewBackend(context, new FrameLayout(context));
                testTextAndFrame(context);
                testButton();
                testImageAndLayoutGroup();
                testMeasureCache(context);
                startCallbacksThenRecycle();
            } catch (Throwable failure) {
                result.putString("stack", Log.getStackTraceString(failure));
            }
        });
        SystemClock.sleep(AlienGestureClassifier.LONG_PRESS_MIN_MS + 100);
        runOnMainSync(() -> {
            try {
                if (!result.containsKey("stack")) {
                    check(reused.getTranslationX() == 0f && reused.getAlpha() == 1f,
                        "old animators must not mutate a reused view");
                    check(taps == 0 && longPresses == 0, "old bindings must not fire after reuse");
                }
            } catch (Throwable failure) {
                result.putString("stack", Log.getStackTraceString(failure));
            } finally {
                if (backend != null) {
                    backend.clearAll();
                    backend.destroy();
                }
            }
        });
        if (!result.containsKey("stack")) result.putString("stream", "BackendReuseTest PASS\n");
        finish(result.containsKey("stack") ? Activity.RESULT_CANCELED : Activity.RESULT_OK, result);
    }

    private void testTextAndFrame(Context context) {
        backend.createView(1, AmProtocol.VIEW_TEXT);
        TextView text = (TextView) backend.getMountedView(1);
        int viewId = text.getId();
        int gravity = text.getGravity();
        int maxLines = text.getMaxLines();
        Typeface face = text.getTypeface();
        backend.setPropString(1, AmProtocol.PROP_TEXT, "old text");
        backend.setPropInt(1, AmProtocol.PROP_FG_RGBA, 0xff0000ff);
        backend.setPropInt(1, AmProtocol.PROP_FONT_SIZE_Q4, 500);
        TextView reference = new TextView(context);
        backend.setPropInt(1, AmProtocol.PROP_FONT_WEIGHT, 900);
        reference.setTypeface(null, Typeface.BOLD);
        check(text.getTypeface() == reference.getTypeface(), "bold uses TextView's protocol font");
        backend.setPropInt(1, AmProtocol.PROP_FONT_WEIGHT, 400);
        reference.setTypeface(null, Typeface.NORMAL);
        check(text.getTypeface() == reference.getTypeface(), "in-place normal weight matches TextView");
        backend.setPropInt(1, AmProtocol.PROP_TEXT_ALIGN, 2);
        backend.setPropInt(1, AmProtocol.PROP_MAX_LINES, 1);
        backend.setPropInt(1, AmProtocol.PROP_ENABLED, 0);
        backend.setPropInt(1, AmProtocol.PROP_OPACITY_Q8, 128);
        backend.setPropInt(1, AmProtocol.PROP_ROTATE_Q4, 1440);
        backend.setPropInt(1, AmProtocol.PROP_SCALE_Q8, 180);
        backend.setPropString(1, AmProtocol.PROP_TEST_ID, "old tag");
        backend.setFrame(1, 0, 0, 320, 160);
        checkPivot(text);
        backend.setFrame(1, 128, 256, 320, 160);
        checkPivot(text);
        Configuration config = new Configuration(context.getResources().getConfiguration());
        config.fontScale += 0.5f;
        config.densityDpi += 160;
        check(backend.refreshConfiguration(config), "configuration changed");
        backend.setFrame(1, 128, 256, 320, 160);
        checkPivot(text);
        backend.setPropInt(1, AmProtocol.PROP_FONT_SIZE_Q4, 500);
        check(text.getTextSize() == backend.fontQ4ToPx(500), "same Q4 size must use new scale");
        backend.destroyView(1);
        backend.createView(2, AmProtocol.VIEW_TEXT);
        check(backend.getMountedView(2) == text && text.getId() == viewId, "reuse the view and ID");
        backend.createView(3, AmProtocol.VIEW_TEXT);
        check(backend.getMountedView(3).getId() != viewId, "simultaneous views have unique IDs");
        check(text.length() == 0 && text.getCurrentTextColor() == Color.BLACK
            && text.getTextSize() == backend.fontQ4ToPx(224) && text.getTypeface() == face
            && text.getGravity() == gravity && text.getMaxLines() == maxLines, "restore text defaults");
        check(text.getTag() == null && text.isEnabled() && text.getAlpha() == 1f
            && text.getRotation() == 0f && text.getScaleX() == 1f && text.getScaleY() == 1f
            && !text.isPivotSet(), "restore common defaults and implicit pivot");
        /* Lazy-pivot verification: untransformed view never pins an explicit pivot on setFrame;
         * activating scale/rotate AFTER setFrame lazily centers the pivot on demand. */
        backend.setFrame(2, 0, 0, 320, 160);
        check(!text.isPivotSet(), "lazy-pivot skips explicit setPivot on untransformed view");
        backend.setPropInt(2, AmProtocol.PROP_SCALE_Q8, 512);
        check(text.isPivotSet(), "lazy-pivot materializes explicit pivot when scale activates");
        checkPivot(text);
        backend.destroyView(2);
        backend.destroyView(3);
        backend.onTrimMemory(15);
        backend.onTrimMemory(40);
    }

    private void checkPivot(View view) {
        check(view.getPivotX() == backend.q4ToPx(320) * 0.5f
            && view.getPivotY() == backend.q4ToPx(160) * 0.5f, "keep centered pivot");
    }

    private void testButton() {
        backend.createView(1, AmProtocol.VIEW_BUTTON);
        TextView button = (TextView) backend.getMountedView(1);
        android.graphics.drawable.Drawable bg = button.getBackground();
        android.content.res.ColorStateList colors = button.getTextColors();
        int lines = button.getMaxLines();
        int gravity = button.getGravity();
        boolean clickable = button.isClickable();
        float translationZ = button.getTranslationZ();
        // Simulate a theme whose pressed animator has no counterpart for the resting state.
        StateListAnimator states = new StateListAnimator();
        states.addState(new int[] {android.R.attr.state_pressed},
            ObjectAnimator.ofFloat(button, View.TRANSLATION_Z, 19f).setDuration(0));
        button.setStateListAnimator(states);
        button.setPressed(true);
        check(button.getTranslationZ() == 19f, "themed press changed Z");
        Typeface defaultFace = button.getTypeface();
        boolean defaultFakeBold = button.getPaint().isFakeBoldText();
        backend.setPropInt(1, AmProtocol.PROP_BG_RGBA, 0x123456ff);
        backend.setPropInt(1, AmProtocol.PROP_FG_RGBA, 0xfedcbaff);
        backend.setPropInt(1, AmProtocol.PROP_FONT_WEIGHT, 900);
        backend.setPropInt(1, AmProtocol.PROP_MAX_LINES, 1);
        backend.setPropInt(1, AmProtocol.PROP_TEXT_ALIGN, 2);
        backend.bindEvent(1, AmProtocol.EV_TAP, 0, 1);
        backend.destroyView(1);
        backend.createView(2, AmProtocol.VIEW_BUTTON);
        check(backend.getMountedView(2) == button && button.getBackground() == bg
            && button.getTextColors() == colors && button.getTypeface() == defaultFace
            && button.getPaint().isFakeBoldText() == defaultFakeBold
            && button.getMaxLines() == lines
            && button.getGravity() == gravity && button.isClickable() == clickable
            && button.getTranslationZ() == translationZ, "restore themed button");
        int themed = button.getCurrentTextColor();
        backend.setPropInt(2, AmProtocol.PROP_FG_RGBA, (themed << 8) | (themed >>> 24));
        check(!button.getTextColors().isStateful(), "explicit color equal to the themed color replaces the state list");
        backend.destroyView(2);

        // Verify buttonPool capacity (>= 64, up to MAX_VIEW_POOL=96) avoids overflow on multi-button dense rows.
        final int denseCount = 64;
        View[] dense = new View[denseCount];
        for (int i = 0; i < denseCount; i++) {
            backend.createView(100 + i, AmProtocol.VIEW_BUTTON);
            dense[i] = backend.getMountedView(100 + i);
        }
        for (int i = 0; i < denseCount; i++) {
            backend.destroyView(100 + i);
        }
        for (int i = 0; i < denseCount; i++) {
            backend.createView(200 + i, AmProtocol.VIEW_BUTTON);
            check(backend.getMountedView(200 + i) == dense[denseCount - 1 - i],
                "buttonPool recycles 64 simultaneous buttons without overflow");
        }
        for (int i = 0; i < denseCount; i++) {
            backend.destroyView(200 + i);
        }
    }

    private void testImageAndLayoutGroup() {
        backend.createView(1, AmProtocol.VIEW_IMAGE);
        ImageView image = (ImageView) backend.getMountedView(1);
        backend.setPropString(1, AmProtocol.PROP_ASSET_ID, "android:drawable/ic_menu_add");
        check(image.getDrawable() != null, "loaded a framework drawable");
        backend.setPropString(1, AmProtocol.PROP_ASSET_ID, "icon:missing");
        backend.setPropInt(1, AmProtocol.PROP_FG_RGBA, 0xff0000ff);
        backend.setPropInt(1, AmProtocol.PROP_RADIUS_Q4, 96);
        check(image.getImageTintList() != null && image.getClipToOutline(), "image mutations applied");
        backend.destroyView(1);
        backend.createView(2, AmProtocol.VIEW_IMAGE);
        backend.setPropString(2, AmProtocol.PROP_ASSET_ID, "icon:missing");
        check(backend.getMountedView(2) == image && image.getImageTintList() == null
            && image.getDrawable() == null && !image.getClipToOutline(), "reset image and icon record");
        backend.destroyView(2);

        backend.createView(1, AmProtocol.VIEW_BOX);
        backend.createView(2, AmProtocol.VIEW_TEXT);
        backend.insertChild(1, 2, 0);
        AlienLayoutViewGroup box = (AlienLayoutViewGroup) backend.getMountedView(1);
        backend.setPropInt(1, AmProtocol.PROP_CLIP, 1);
        backend.setPropInt(1, AmProtocol.PROP_CLIP, 0);
        check(!box.getClipToOutline() && box.getOutlineProvider() == ViewOutlineProvider.BOUNDS,
            "unclipping does not remove the live shadow outline");
        backend.setPropInt(1, AmProtocol.PROP_CLIP, 1);
        backend.setPropInt(2, AmProtocol.PROP_FG_RGBA, 0x000000ff);
        backend.setPropString(1, AmProtocol.PROP_A11Y_ROLE, "chrome:chip_active");
        TextView child = (TextView) backend.getMountedView(2);
        check(child.getCurrentTextColor() != Color.BLACK, "chrome set a custom tint");
        backend.setPropInt(2, AmProtocol.PROP_FG_RGBA, 0x000000ff);
        check(child.getCurrentTextColor() == Color.BLACK, "explicit color restores pre-tint color after chrome");
        backend.setPropString(1, AmProtocol.PROP_A11Y_ROLE, "chrome:card");
        backend.setPropInt(1, AmProtocol.PROP_Z_INDEX, 8);
        box.setSurfaceBounds(320, 480, 512, 640);
        backend.removeChild(1, 2);
        backend.destroyView(2);
        backend.destroyView(1);
        backend.createView(3, AmProtocol.VIEW_HSTACK);
        check(backend.getMountedView(3) == box && box.getElevation() == 0f
            && box.getZ() == 0f && box.getBackground() == null
            && box.getOutlineProvider() == ViewOutlineProvider.BACKGROUND && !box.getClipToOutline()
            && !box.getClipChildren() && !box.getClipToPadding() && box.getSurfaceHeightPx() == -1
            && box.getWindowOriginYQ4() == 0 && box.getLogicalBaseYQ4() == 0,
            "reset group chrome, clipping and surface overrides");
        backend.destroyView(3);
    }

    private void testMeasureCache(Context context) {
        // "Aa" and "BB" have the same Java String hash but different glyph widths.
        MeasuredSize a = backend.measureText(0, 400, 224, 0, 0, "Aa");
        MeasuredSize b = backend.measureText(0, 400, 224, 0, 0, "BB");
        check(a != b && a == backend.measureText(0, 400, 224, 0, 0, new String("Aa"))
            && b == backend.measureText(0, 400, 224, 0, 0, "BB"), "cache compares text, not hash alone");
        check(a != backend.measureText(1, 400, 224, 0, 0, "Aa")
            && a != backend.measureText(0, 600, 224, 0, 0, "Aa")
            && a != backend.measureText(0, 400, 225, 0, 0, "Aa")
            && a != backend.measureText(0, 400, (1 << 30) | 224, 0, 0, "Aa")
            && a != backend.measureText(0, 400, 224, 1, 0, "Aa")
            && a != backend.measureText(0, 400, 224, 0, 1, "Aa"), "all measurement inputs key the cache");
        check(AndroidViewTypes.isSimplePrintableAscii("3m \u00B7 42 likes \u2014 caf\u00E9\u2026"),
            "fast-measure admits Latin-1 / General Punctuation metadata rows");
        check(!AndroidViewTypes.isSimplePrintableAscii("line1\nline2")
            && !AndroidViewTypes.isSimplePrintableAscii("a\u2028b"),
            "fast-measure rejects line breaks");
        check(backend.refreshConfiguration(context.getResources().getConfiguration()), "restore configuration");
        check(a != backend.measureText(0, 400, 224, 0, 0, "Aa"), "invalidate cached sizes after configuration change");
    }

    private void startCallbacksThenRecycle() {
        backend.setProfile(AmProtocol.PROFILE_WAVE3_V1);
        backend.setTapListener((node, handler, epoch) -> taps++);
        backend.setLongPressListener((node, handler, epoch) -> longPresses++);
        backend.createView(1, AmProtocol.VIEW_SPACER);
        backend.setPropString(1, AmProtocol.PROP_A11Y_LABEL, "old label");
        backend.bindEvent(1, AmProtocol.EV_TAP, 7, 1);
        backend.bindEvent(1, AmProtocol.EV_LONG_PRESS, 9, 1);
        View old = backend.getMountedView(1);
        long now = SystemClock.uptimeMillis();
        MotionEvent down = MotionEvent.obtain(now, now, MotionEvent.ACTION_DOWN, 1f, 1f, 0);
        old.dispatchTouchEvent(down);
        down.recycle();
        backend.setFrame(1, 0, 0, 320, 160);
        backend.setPropInt(1, AmProtocol.PROP_ANIM_DURATION_MS, 300);
        backend.setPropInt(1, AmProtocol.PROP_TRANSLATE_X_Q4, 160);
        backend.setPropInt(1, AmProtocol.PROP_OPACITY_Q8, 128);
        backend.setPropInt(1, AmProtocol.PROP_OPACITY_Q8, 255);
        backend.setPropInt(1, AmProtocol.PROP_OPACITY_Q8, 96);
        backend.setPropInt(1, AmProtocol.PROP_A11Y_TRAITS, AmProtocol.A11Y_TRAIT_HIDDEN);
        check(old.getContentDescription() == null && old.getAccessibilityDelegate() == null,
            "hiding clears the old accessibility metadata immediately");
        backend.destroyView(1);
        backend.createView(1, AmProtocol.VIEW_SPACER);
        reused = backend.getMountedView(1);
        check(reused == old && !reused.performClick() && !reused.isPressed()
            && reused.getContentDescription() == null && reused.getAccessibilityDelegate() == null
            && reused.getImportantForAccessibility() == View.IMPORTANT_FOR_ACCESSIBILITY_AUTO,
            "old gestures and TalkBack state do not follow the view");
        // Rebind the same ID so a stale runnable would have a live handler to target.
        backend.bindEvent(1, AmProtocol.EV_LONG_PRESS, 11, 2);
    }

    private static void check(boolean condition, String message) {
        if (!condition) throw new AssertionError(message);
    }
}
