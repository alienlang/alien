package com.alien.touch.sdk;

import android.animation.ObjectAnimator;
import android.animation.StateListAnimator;
import android.app.Activity;
import android.app.Instrumentation;
import android.content.Context;
import android.content.res.Configuration;
import android.graphics.Color;
import android.graphics.Typeface;
import android.graphics.drawable.ColorDrawable;
import android.graphics.drawable.Drawable;
import android.graphics.drawable.GradientDrawable;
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
import com.alien.touch.sdk.AndroidViewTypes.NodeRecord;
import com.alien.touch.sdk.AndroidViewTypes.RoundRectOutlineProvider;
import java.util.IdentityHashMap;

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
                testChromeImageTintRestore(context);
                testBackgroundPoolingAndBatching();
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
        TextView text = (TextView) mount(1, AmProtocol.VIEW_TEXT);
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
        check(mount(2, AmProtocol.VIEW_TEXT) == text && text.getId() == viewId, "reuse the view and ID");
        check(mount(3, AmProtocol.VIEW_TEXT).getId() != viewId, "unique live IDs");
        check(text.length() == 0 && text.getCurrentTextColor() == Color.BLACK
            && text.getTextSize() == backend.fontQ4ToPx(224) && text.getTypeface() == face
            && text.getGravity() == gravity && text.getMaxLines() == maxLines, "restore text defaults");
        check(text.getTag() == null && text.isEnabled() && text.getAlpha() == 1f
            && text.getRotation() == 0f && text.getScaleX() == 1f && text.getScaleY() == 1f
            && !text.isPivotSet(), "restore common defaults and implicit pivot");
        backend.setFrame(2, 0, 0, 320, 160);
        check(!text.isPivotSet(), "implicit pivot before transform");
        backend.setPropInt(2, AmProtocol.PROP_SCALE_Q8, 512);
        check(text.isPivotSet(), "scale sets the pivot");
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
        TextView button = (TextView) mount(1, AmProtocol.VIEW_BUTTON);
        check(button.getStateListAnimator() == null, "no initial state animator");
        Drawable bg = button.getBackground();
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
        check(mount(2, AmProtocol.VIEW_BUTTON) == button && button.getBackground() == bg
            && button.getTextColors() == colors && button.getTypeface() == defaultFace
            && button.getPaint().isFakeBoldText() == defaultFakeBold
            && button.getMaxLines() == lines
            && button.getGravity() == gravity && button.isClickable() == clickable
            && button.getTranslationZ() == translationZ, "restore themed button");
        int themed = button.getCurrentTextColor();
        backend.setPropInt(2, AmProtocol.PROP_FG_RGBA, (themed << 8) | (themed >>> 24));
        check(!button.getTextColors().isStateful(), "same explicit color replaces state list");
        for (int i = 0; i < 2; i++) {
            backend.setPropInt(2, AmProtocol.PROP_FONT_SIZE_Q4, 320);
            backend.setPropInt(2, AmProtocol.PROP_MAX_LINES, 2);
            backend.setPropInt(2, AmProtocol.PROP_TEXT_ALIGN, 1);
        }
        check(button.getTextSize() == backend.fontQ4ToPx(320) && button.getMaxLines() == 2,
            "PooledButton prop dedup preserves applied typography");
        backend.destroyView(2);

        View[] dense = new View[64];
        for (int i = 0; i < dense.length; i++) dense[i] = mount(100 + i, AmProtocol.VIEW_BUTTON);
        for (int i = 0; i < dense.length; i++) backend.destroyView(100 + i);
        for (int i = 0; i < dense.length; i++) {
            check(mount(200 + i, AmProtocol.VIEW_BUTTON) == dense[dense.length - 1 - i], "64-button LIFO");
        }
        for (int i = 0; i < dense.length; i++) backend.destroyView(200 + i);
    }

    private void testImageAndLayoutGroup() {
        ImageView image = (ImageView) mount(1, AmProtocol.VIEW_IMAGE);
        backend.setPropString(1, AmProtocol.PROP_ASSET_ID, "android:drawable/ic_menu_add");
        check(image.getDrawable() == null, "reject qualified resources");
        AndroidViewTypes.setNodeImageResource(backend.node(1), android.R.drawable.ic_menu_add);
        check(image.getDrawable() != null, "framework drawable");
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

        AlienLayoutViewGroup box = (AlienLayoutViewGroup) mount(1, AmProtocol.VIEW_BOX);
        TextView child = (TextView) mount(2, AmProtocol.VIEW_TEXT);
        backend.insertChild(1, 2, 0);
        backend.setPropInt(1, AmProtocol.PROP_CLIP, 1);
        backend.setPropInt(1, AmProtocol.PROP_CLIP, 0);
        check(!box.getClipToOutline() && box.getOutlineProvider() == ViewOutlineProvider.BOUNDS,
            "unclipping does not remove the live shadow outline");
        backend.setPropInt(1, AmProtocol.PROP_CLIP, 1);
        backend.setPropInt(2, AmProtocol.PROP_FG_RGBA, 0x000000ff);
        backend.setPropString(1, AmProtocol.PROP_A11Y_ROLE, "chrome:chip_active");
        check(child.getCurrentTextColor() != Color.BLACK, "chrome tint");
        backend.setPropInt(2, AmProtocol.PROP_FG_RGBA, 0x000000ff);
        check(child.getCurrentTextColor() == Color.BLACK, "explicit color restores pre-tint color after chrome");
        backend.setPropString(1, AmProtocol.PROP_A11Y_ROLE, "chrome:card");
        backend.setPropInt(1, AmProtocol.PROP_Z_INDEX, 8);
        box.setSurfaceBounds(320, 480, 512, 640);
        backend.removeChild(1, 2);
        backend.destroyView(2);
        backend.destroyView(1);
        check(mount(3, AmProtocol.VIEW_HSTACK) == box && box.getElevation() == 0f
            && box.getZ() == 0f && box.getBackground() == null
            && box.getOutlineProvider() == ViewOutlineProvider.BACKGROUND && !box.getClipToOutline()
            && !box.getClipChildren() && !box.getClipToPadding() && box.getSurfaceHeightPx() == -1
            && box.getWindowOriginYQ4() == 0 && box.getLogicalBaseYQ4() == 0,
            "reset group chrome, clipping and surface overrides");
        backend.destroyView(3);
    }

    private static NodeRecord addImage(FrameLayout group, IdentityHashMap<View, NodeRecord> index, boolean icon) {
        ImageView view = new ImageView(group.getContext());
        NodeRecord rec = new NodeRecord(view, AmProtocol.VIEW_IMAGE);
        rec.isIcon = icon;
        index.put(view, rec);
        group.addView(view);
        return rec;
    }

    private static boolean dirtyTint(NodeRecord rec) {
        return (rec.dirtyFlags & AndroidViewTypes.DIRTY_IMAGE_TINT) != 0;
    }

    /** Use the same identity index as the backend, including an untracked child. */
    private void testChromeImageTintRestore(Context context) {
        FrameLayout group = new FrameLayout(context);
        IdentityHashMap<View, NodeRecord> map = new IdentityHashMap<>();
        NodeRecord plain = addImage(group, map, true);
        NodeRecord authored = addImage(group, map, true);
        authored.hasFgColor = true;
        authored.fgColorArgb = 0xFF112233;
        NodeRecord photo = addImage(group, map, false);
        ImageView untracked = new ImageView(context);
        group.addView(untracked);

        AndroidViewChromeStyle.walkChrome(group, 0xFF1D192B, AndroidViewTypes.M3_TINT_LIGHT, map, null, 1,
            null, 0L, null, 0L, false);
        for (NodeRecord r : new NodeRecord[]{plain, authored}) {
            check(((ImageView) r.view).getImageTintList() == AndroidViewTypes.M3_TINT_LIGHT && dirtyTint(r),
                "chrome overrides icon tint");
        }
        ImageView image = (ImageView) photo.view;
        check(image.getImageTintList() == null && !dirtyTint(photo), "skip photo");
        check(untracked.getImageTintList() == AndroidViewTypes.M3_TINT_LIGHT, "tint untracked");

        AndroidViewChromeStyle.clearM3ChildTints(group, map);
        check(((ImageView) plain.view).getImageTintList() == null && !dirtyTint(plain), "clear icon");
        ImageView icon = (ImageView) authored.view;
        check(icon.getImageTintList() != null && icon.getImageTintList().getDefaultColor() == 0xFF112233
            && dirtyTint(authored), "restore authored tint");
        check(image.getImageTintList() == null && !dirtyTint(photo), "photo stays untinted");
        check(untracked.getImageTintList() == null, "clear untracked");

        backend.createView(410, AmProtocol.VIEW_BOX);
        ImageView mountedIcon = (ImageView) mount(411, AmProtocol.VIEW_IMAGE);
        backend.insertChild(410, 411, 0);
        backend.beginApplyBatch();
        backend.setPropString(410, AmProtocol.PROP_A11Y_ROLE, "chrome:chip_active");
        backend.setPropString(411, AmProtocol.PROP_ASSET_ID, "icon:heart");
        backend.endApplyBatch();
        backend.onCommitPublished(1L, 0L, 1L);
        check(mountedIcon.getImageTintList() == AndroidViewTypes.M3_TINT_LIGHT,
            "tint icon assigned after active role");
        backend.beginApplyBatch();
        backend.setPropString(410, AmProtocol.PROP_A11Y_ROLE, "chrome:chip");
        backend.endApplyBatch();
        backend.onCommitPublished(1L, 0L, 2L);
        check(mountedIcon.getImageTintList() == null, "inactive chip clears tint");
        backend.removeChild(410, 411);
        backend.destroyView(411);
        backend.destroyView(410);
    }

    private View mount(int id, int kind) {
        backend.createView(id, kind);
        return backend.getMountedView(id);
    }

    private void testBackgroundPoolingAndBatching() {
        View box = mount(500, AmProtocol.VIEW_BOX);
        backend.setPropInt(500, AmProtocol.PROP_BG_RGBA, 0x112233ff);
        check(box.getBackground() instanceof ColorDrawable
            && ((ColorDrawable) box.getBackground()).getColor() == 0xFF112233,
            "solid background fast path");
        backend.setPropInt(500, AmProtocol.PROP_RADIUS_Q4, 128);
        Drawable grad1 = box.getBackground();
        check(grad1 instanceof GradientDrawable, "rounded background");
        backend.setPropInt(500, AmProtocol.PROP_RADIUS_Q4, 0);
        check(box.getBackground() instanceof ColorDrawable, "clear radius");
        backend.destroyView(500);

        View box2 = mount(501, AmProtocol.VIEW_BOX);
        backend.setPropInt(501, AmProtocol.PROP_BG_RGBA, 0x445566ff);
        backend.setPropInt(501, AmProtocol.PROP_RADIUS_Q4, 64);
        check(box2.getBackground() == grad1, "reuse gradient");
        backend.destroyView(501);

        ImageView img1 = (ImageView) mount(502, AmProtocol.VIEW_IMAGE);
        backend.setPropInt(502, AmProtocol.PROP_RADIUS_Q4, 96);
        ViewOutlineProvider op1 = img1.getOutlineProvider();
        check(op1 instanceof RoundRectOutlineProvider, "round image");
        backend.setPropInt(502, AmProtocol.PROP_RADIUS_Q4, 0);
        check(!img1.getClipToOutline() && img1.getOutlineProvider() == ViewOutlineProvider.BACKGROUND,
            "clear image radius without fill");
        ImageView img2 = (ImageView) mount(503, AmProtocol.VIEW_IMAGE);
        backend.setPropInt(503, AmProtocol.PROP_RADIUS_Q4, 160);
        check(img2.getOutlineProvider() == op1 && img2.getClipToOutline(), "reuse rounded outline");
        backend.setPropInt(503, AmProtocol.PROP_BG_RGBA, 0x112233ff);
        backend.unsetProp(503, AmProtocol.PROP_RADIUS_Q4);
        check(!img2.getClipToOutline() && img2.getOutlineProvider() == ViewOutlineProvider.BACKGROUND,
            "clear image radius with fill");
        backend.destroyView(502);
        backend.destroyView(503);

        View cardBox = mount(511, AmProtocol.VIEW_BOX);
        backend.beginApplyBatch();
        backend.setPropString(511, AmProtocol.PROP_A11Y_ROLE, "chrome:card");
        backend.setPropInt(511, AmProtocol.PROP_CLIP, 1);
        backend.endApplyBatch();
        check(cardBox.getOutlineProvider() instanceof RoundRectOutlineProvider && cardBox.getClipToOutline(),
            "round card");
        backend.setPropString(511, AmProtocol.PROP_A11Y_ROLE, "");
        check(cardBox.getOutlineProvider() == ViewOutlineProvider.BOUNDS && cardBox.getClipToOutline(),
            "card removal restores bounds clip");
        backend.destroyView(511);

        View batched = mount(504, AmProtocol.VIEW_BOX);
        backend.beginApplyBatch();
        backend.setPropInt(504, AmProtocol.PROP_BG_RGBA, 0xabcdefFF);
        backend.setPropInt(504, AmProtocol.PROP_RADIUS_Q4, 128);
        backend.setPropInt(504, AmProtocol.PROP_BORDER_W_Q4, 16);
        backend.setPropInt(504, AmProtocol.PROP_BORDER_RGBA, 0x102030ff);
        check(batched.getBackground() == null, "defer fill");
        backend.endApplyBatch();
        check(batched.getBackground() instanceof GradientDrawable, "flush fill");
        backend.destroyView(504);

        View aborted = mount(508, AmProtocol.VIEW_BOX);
        backend.beginApplyBatch();
        backend.setPropInt(508, AmProtocol.PROP_BG_RGBA, 0x224466ff);
        backend.onCandidateAborted();
        check(aborted.getBackground() instanceof ColorDrawable
            && ((ColorDrawable) aborted.getBackground()).getColor() == 0xFF224466,
            "abort flushes fill");
        backend.setPropInt(508, AmProtocol.PROP_BG_RGBA, 0x224466ff);
        check(((ColorDrawable) aborted.getBackground()).getColor() == 0xFF224466,
            "repeat fill after abort");
        backend.destroyView(508);

        backend.createView(509, AmProtocol.VIEW_BOX);
        View navView = mount(510, AmProtocol.VIEW_BOX);
        backend.beginApplyBatch();
        backend.setPropString(509, AmProtocol.PROP_A11Y_ROLE, "chrome:root");
        backend.setPropInt(509, AmProtocol.PROP_BG_RGBA, 0xffffffff);
        backend.setPropString(510, AmProtocol.PROP_A11Y_ROLE, "chrome:nav");
        backend.endApplyBatch();
        int lightNav = ((ColorDrawable) navView.getBackground()).getColor();
        backend.beginApplyBatch();
        backend.setPropInt(509, AmProtocol.PROP_BG_RGBA, 0x000000ff);
        backend.endApplyBatch();
        int darkNav = ((ColorDrawable) navView.getBackground()).getColor();
        check(lightNav != darkNav && darkNav == 0xFF141218, "theme flip recolors nav");
        backend.destroyView(510);
        backend.destroyView(509);

        View clippedBox = mount(507, AmProtocol.VIEW_BOX);
        backend.beginApplyBatch();
        backend.setPropInt(507, AmProtocol.PROP_RADIUS_Q4, 96);
        backend.setPropInt(507, AmProtocol.PROP_CLIP, 1);
        backend.setPropInt(507, AmProtocol.PROP_BORDER_W_Q4, 16);
        backend.endApplyBatch();
        check(clippedBox.getClipToOutline() && clippedBox.getOutlineProvider() instanceof RoundRectOutlineProvider
            && clippedBox.getForeground() instanceof GradientDrawable,
            "rounded clip with foreground stroke");
        backend.destroyView(507);
        check(clippedBox.getForeground() == null && !clippedBox.getClipToOutline(), "reset rounded border");

        AlienLayoutViewGroup parent = (AlienLayoutViewGroup) mount(505, AmProtocol.VIEW_BOX);
        View child = mount(506, AmProtocol.VIEW_SPACER);
        backend.insertChild(505, 506, 0);
        backend.setFrame(506, 16, 32, 160, 80);
        int exact = View.MeasureSpec.makeMeasureSpec(1000, View.MeasureSpec.EXACTLY);
        parent.measure(exact, exact);
        parent.layout(0, 0, 1000, 1000);
        android.view.ViewGroup.LayoutParams lp1 = child.getLayoutParams();
        check(lp1 instanceof AlienLayoutViewGroup.AlienLayoutParams, "child gets AlienLayoutParams");
        backend.setFrame(506, 48, 64, 160, 80);
        check(child.getLayoutParams() == lp1
            && child.getLeft() == backend.q4ToPx(48) && child.getTop() == backend.q4ToPx(64)
            && child.getWidth() == backend.q4ToPx(160) && child.getHeight() == backend.q4ToPx(80),
            "move without resize");
        backend.setFrame(506, 64, 80, 320, 120);
        check(child.getLayoutParams() == lp1 && child.isLayoutRequested(),
            "in-place resize requests layout");
        parent.measure(exact, exact);
        parent.layout(0, 0, 1000, 1000);
        check(child.getLeft() == backend.q4ToPx(64) && child.getTop() == backend.q4ToPx(80)
            && child.getMeasuredWidth() == backend.q4ToPx(320) && child.getMeasuredHeight() == backend.q4ToPx(120)
            && child.getWidth() == backend.q4ToPx(320) && child.getHeight() == backend.q4ToPx(120),
            "resize measures and lays out exact bounds");
        backend.removeChild(505, 506);
        backend.destroyView(506);
        backend.destroyView(505);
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
        check(TextMeasureCache.isSimpleSingleLineLtr("3m \u00B7 42 likes \u2014 caf\u00E9\u2026"),
            "fast-measure admits Latin-1 / General Punctuation metadata rows");
        check(!TextMeasureCache.isSimpleSingleLineLtr("line1\nline2")
            && !TextMeasureCache.isSimpleSingleLineLtr("a\u2028b"),
            "fast-measure rejects line breaks");
        check(backend.refreshConfiguration(context.getResources().getConfiguration()), "restore configuration");
        check(a != backend.measureText(0, 400, 224, 0, 0, "Aa"), "invalidate cached sizes after configuration change");
    }

    private void startCallbacksThenRecycle() {
        backend.setProfile(AmProtocol.PROFILE_WAVE3_V1);
        backend.setTapListener((node, handler, epoch) -> taps++);
        backend.setLongPressListener((node, handler, epoch) -> longPresses++);
        View old = mount(1, AmProtocol.VIEW_SPACER);
        backend.setPropString(1, AmProtocol.PROP_A11Y_LABEL, "old label");
        backend.bindEvent(1, AmProtocol.EV_TAP, 7, 1);
        backend.bindEvent(1, AmProtocol.EV_LONG_PRESS, 9, 1);
        long now = SystemClock.uptimeMillis();
        MotionEvent down = MotionEvent.obtain(now, now, MotionEvent.ACTION_DOWN, 1f, 1f, 0);
        old.dispatchTouchEvent(down);
        down.recycle();
        backend.setFrame(1, 0, 0, 320, 160);
        backend.setPropInt(1, AmProtocol.PROP_ANIM_DURATION_MS, 300);
        backend.setPropInt(1, AmProtocol.PROP_TRANSLATE_X_Q4, 160);
        for (int alpha : new int[]{128, 255, 96}) backend.setPropInt(1, AmProtocol.PROP_OPACITY_Q8, alpha);
        backend.setPropInt(1, AmProtocol.PROP_A11Y_TRAITS, AmProtocol.A11Y_TRAIT_HIDDEN);
        check(old.getContentDescription() == null && old.getAccessibilityDelegate() == null,
            "hiding clears the old accessibility metadata immediately");
        backend.destroyView(1);
        reused = mount(1, AmProtocol.VIEW_SPACER);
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
