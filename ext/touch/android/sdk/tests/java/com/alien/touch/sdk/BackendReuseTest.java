package com.alien.touch.sdk;

import android.animation.ObjectAnimator;
import android.animation.StateListAnimator;
import android.app.Activity;
import android.app.Instrumentation;
import android.content.Context;
import android.content.res.ColorStateList;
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
import com.alien.touch.sdk.AndroidViewTypes.NodeRecord;
import com.alien.touch.sdk.AndroidViewTypes.RoundRectOutlineProvider;
import java.util.IdentityHashMap;

import static com.alien.touch.AmProtocol.*;

/** Exercises recycling against Android's real View, RenderNode and TextView. */
public final class BackendReuseTest extends Instrumentation {
    private AndroidViewBackend backend;
    private View reused;
    private int taps, longPresses;

    @Override
    public void onCreate(Bundle arguments) {
        super.onCreate(arguments);
        start();
    }

    /** Run a step on the main thread unless an earlier one failed. */
    private void step(Bundle result, Runnable body) {
        runOnMainSync(() -> {
            try {
                if (!result.containsKey("stack")) body.run();
            } catch (Throwable failure) {
                result.putString("stack", Log.getStackTraceString(failure));
            }
        });
    }

    @Override
    public void onStart() {
        Bundle result = new Bundle();
        step(result, () -> {
            Context context = getTargetContext();
            backend = new AndroidViewBackend(context, new FrameLayout(context));
            for (int kind : new int[]{VIEW_BOX, VIEW_TEXT, VIEW_BUTTON, VIEW_IMAGE, VIEW_SPACER})
                for (int profile : new int[]{PROFILE_LEGACY_V1, PROFILE_WAVE3_V1}) testEveryChange(profile, kind);
            testPages();
            backend.setProfile(PROFILE_LEGACY_V1);
            testTextAndFrame(context);
            testButton();
            testImageAndLayoutGroup();
            testChromeImageTintRestore(context);
            testBackgroundPoolingAndBatching();
            testMeasureCache(context);
            startCallbacksThenRecycle();
        });
        SystemClock.sleep(AlienGestureClassifier.LONG_PRESS_MIN_MS + 100);
        step(result, () -> check(reused.getTranslationX() == 0f && reused.getAlpha() == 1f
            && taps + longPresses == 0, "old animators and bindings stop at reuse"));
        runOnMainSync(() -> {
            if (backend == null) return;
            backend.clearAll();
            backend.destroy();
        });
        if (!result.containsKey("stack")) result.putString("stream", "BackendReuseTest PASS\n");
        finish(result.containsKey("stack") ? Activity.RESULT_CANCELED : Activity.RESULT_OK, result);
    }

    /** What TalkBack, touch and drawing read, objects by identity. Touch listeners have no getter. */
    private static final String[] STATE = ("isEnabled isClickable isLongClickable isFocusable isSelected isPressed"
        + " getContentDescription getImportantForAccessibility getAccessibilityDelegate getAccessibilityLiveRegion"
        + " isAccessibilityHeading isScreenReaderFocusable getStateDescription getVisibility getTag getAlpha isPivotSet"
        + " getElevation getTranslationX getTranslationY getTranslationZ getRotation getScaleX getScaleY getBackground"
        + " getForeground getOutlineProvider getClipToOutline getClipChildren getClipToPadding getText getTextSize"
        + " getTypeface getGravity getMaxLines getTextColors getDrawable getImageTintList getScaleType getPaddingLeft"
        + " getPaddingTop getPaddingRight getPaddingBottom getStateListAnimator hasOnClickListeners").split(" ");
    private static final String[] ROLES = {"button", "header", "chrome:nav", "chrome:chip_active", "chrome:card"};

    private static String state(View v) {
        StringBuilder out = new StringBuilder();
        for (String name : STATE) {
            try {
                Object x = v.getClass().getMethod(name).invoke(v);
                if (x instanceof ColorStateList && !((ColorStateList) x).isStateful())
                    x = ((ColorStateList) x).getDefaultColor();
                out.append(name).append('=').append(x).append(' ');
            } catch (NoSuchMethodException absent) { // not on this view or OS
            } catch (ReflectiveOperationException e) { throw new AssertionError(name, e); }
        }
        return out.toString();
    }

    /** The state of a new node after its first frame. Layout parameters stay until then, as nothing can clear them. */
    private String framed(int kind) {
        View v = mount(2, kind);
        backend.setFrame(2, 0, 32, 320, 160);
        FrameLayout.LayoutParams at = (FrameLayout.LayoutParams) v.getLayoutParams();
        String now = System.identityHashCode(v) + " " + at.width + "x" + at.height + " " + at.leftMargin + ","
            + at.topMargin + " " + at.gravity + " " + state(v);
        destroy(2);
        return now;
    }

    /** After any one change, and then after all of them, a used view reads as it did before its first use. */
    private void testEveryChange(int profile, int kind) {
        backend.onTrimMemory(80); // empty pools
        String fresh = framed(kind);
        backend.setProfile(profile);
        int all = PROP_IMAGE_PLACEHOLDER + 1;
        for (int n = 0; n < 4 * all; n++) {
            int value = new int[]{0, 3, 4, 500}[n / all], change = n % all + 1;
            View v = mount(1, kind);
            for (int i = change == all ? 1 : change; i <= change; i++) {
                if (i <= PROP_FOCUSED) set(1, i, value);
                else if (i <= PROP_FOCUSED + EV_DOUBLE_TAP) backend.bindEvent(1, i - PROP_FOCUSED, value, 1);
                else if (i >= PROP_TEXT) set(1, i, "icon:heart");
                else set(1, PROP_A11Y_ROLE, ROLES[i % ROLES.length]);
                backend.setFrame(1, value, 0, 320, 160);
            }
            destroy(1);
            String now = framed(kind);
            check(now.equals(fresh), "kind " + kind + " change " + change + ", " + value + ":\n" + fresh + "\n" + now);
        }
    }

    /** A tab change mounts the new page of six before the old one goes, so later pages are built from used views. */
    private void testPages() {
        backend.onTrimMemory(80);
        IdentityHashMap<View, String> first = new IdentityHashMap<>();
        for (int id = 0; id < 48; id++) {
            View v = mount(id, id % 6 < 2 ? VIEW_BUTTON : VIEW_TEXT, PROP_TEXT, "Item");
            String now = state(v), old = first.putIfAbsent(v, now);
            check(v.getImportantForAccessibility() <= View.IMPORTANT_FOR_ACCESSIBILITY_YES
                && (old == null ? id < 12 : old.equals(now)), "row " + id + ": " + now + "\n" + old);
            for (int i = id - 5; id % 6 == 5 && i <= id; i++) {
                destroy(i - 6);
                set(i, PROP_A11Y_LABEL, "old", PROP_A11Y_TRAITS, A11Y_TRAIT_HIDDEN);
            }
        }
        for (int id = 42; id < 48; id++) destroy(id);
    }

    private void testTextAndFrame(Context context) {
        TextView text = (TextView) mount(1, VIEW_TEXT);
        int viewId = text.getId();
        set(1, PROP_TEXT, "old text", PROP_FG_RGBA, 0xff0000ff, PROP_FONT_SIZE_Q4, 500);
        TextView reference = new TextView(context);
        for (int style : new int[]{Typeface.BOLD, Typeface.NORMAL}) {
            set(1, PROP_FONT_WEIGHT, style == Typeface.BOLD ? 900 : 400);
            reference.setTypeface(null, style);
            check(text.getTypeface() == reference.getTypeface(), "style " + style + " uses TextView's protocol font");
        }
        set(1, PROP_TEXT_ALIGN, 2, PROP_MAX_LINES, 1, PROP_ENABLED, 0, PROP_OPACITY_Q8, 128, PROP_ROTATE_Q4, 1440,
            PROP_SCALE_Q8, 180, PROP_TEST_ID, "old tag");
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
        set(1, PROP_FONT_SIZE_Q4, 500);
        check(text.getTextSize() == backend.fontQ4ToPx(500), "same Q4 size must use new scale");
        destroy(1);
        check(mount(2, VIEW_TEXT) == text && text.getId() == viewId, "reuse the view and ID");
        check(mount(3, VIEW_TEXT).getId() != viewId, "unique live IDs");
        check(text.getTextSize() == backend.fontQ4ToPx(224), "restore the size at the new scale");
        backend.setFrame(2, 0, 0, 320, 160);
        check(!text.isPivotSet(), "implicit pivot before transform");
        set(2, PROP_SCALE_Q8, 512);
        checkPivot(text);
        destroy(2, 3);
        backend.onTrimMemory(15);
        backend.onTrimMemory(40);
    }

    private void checkPivot(View view) {
        check(view.isPivotSet() && view.getPivotX() == backend.q4ToPx(320) * 0.5f
            && view.getPivotY() == backend.q4ToPx(160) * 0.5f, "set and keep a centered pivot");
    }

    private void testButton() {
        TextView button = (TextView) mount(1, VIEW_BUTTON);
        check(button.getStateListAnimator() == null, "no initial state animator");
        // Simulate a theme whose pressed animator has no counterpart for the resting state.
        StateListAnimator states = new StateListAnimator();
        states.addState(new int[] {android.R.attr.state_pressed},
            ObjectAnimator.ofFloat(button, View.TRANSLATION_Z, 19f).setDuration(0));
        button.setStateListAnimator(states);
        String unused = state(button);
        button.setPressed(true);
        check(button.getTranslationZ() == 19f, "themed press changed Z");
        boolean defaultFakeBold = button.getPaint().isFakeBoldText();
        set(1, PROP_BG_RGBA, 0x123456ff, PROP_FG_RGBA, 0xfedcbaff, PROP_FONT_WEIGHT, 900, PROP_MAX_LINES, 1,
            PROP_TEXT_ALIGN, 2);
        backend.bindEvent(1, EV_TAP, 0, 1);
        destroy(1);
        check(mount(2, VIEW_BUTTON) == button && state(button).equals(unused)
            && button.getPaint().isFakeBoldText() == defaultFakeBold, "restore themed button");
        int themed = button.getCurrentTextColor();
        set(2, PROP_FG_RGBA, (themed << 8) | (themed >>> 24));
        check(!button.getTextColors().isStateful(), "same explicit color replaces state list");
        for (int i = 0; i < 2; i++) set(2, PROP_FONT_SIZE_Q4, 320, PROP_MAX_LINES, 2, PROP_TEXT_ALIGN, 1);
        check(button.getTextSize() == backend.fontQ4ToPx(320) && button.getMaxLines() == 2,
            "PooledButton prop dedup preserves applied typography");
        destroy(2);

        View[] dense = new View[64];
        for (int i = 0; i < 64; i++) dense[i] = mount(100 + i, VIEW_BUTTON);
        for (int i = 0; i < 64; i++) destroy(100 + i);
        for (int i = 0; i < 64; i++) check(mount(200 + i, VIEW_BUTTON) == dense[63 - i], "64-button LIFO");
        for (int i = 0; i < 64; i++) destroy(200 + i);
    }

    private void testImageAndLayoutGroup() {
        ImageView image = (ImageView) mount(1, VIEW_IMAGE, PROP_ASSET_ID, "android:drawable/ic_menu_add");
        check(image.getDrawable() == null, "reject qualified resources");
        AndroidViewTypes.setNodeImageResource(backend.node(1), android.R.drawable.ic_menu_add);
        check(image.getDrawable() != null, "framework drawable");
        set(1, PROP_ASSET_ID, "icon:missing", PROP_FG_RGBA, 0xff0000ff, PROP_RADIUS_Q4, 96);
        check(image.getImageTintList() != null && image.getClipToOutline(), "image mutations applied");
        destroy(1);
        check(mount(2, VIEW_IMAGE, PROP_ASSET_ID, "icon:missing") == image && image.getImageTintList() == null
            && image.getDrawable() == null, "reset image and icon record");
        destroy(2);

        AlienLayoutViewGroup box = (AlienLayoutViewGroup) mount(1, VIEW_BOX);
        TextView child = (TextView) mount(2, VIEW_TEXT);
        backend.insertChild(1, 2, 0);
        set(1, PROP_CLIP, 1, PROP_CLIP, 0);
        checkOutline(box, ViewOutlineProvider.BOUNDS, false, "unclipping does not remove the live shadow outline");
        set(1, PROP_CLIP, 1);
        set(2, PROP_FG_RGBA, 0x000000ff);
        set(1, PROP_A11Y_ROLE, "chrome:chip_active");
        check(child.getCurrentTextColor() != Color.BLACK, "chrome tint");
        set(2, PROP_FG_RGBA, 0x000000ff);
        check(child.getCurrentTextColor() == Color.BLACK, "explicit color restores pre-tint color after chrome");
        set(1, PROP_A11Y_ROLE, "chrome:card", PROP_Z_INDEX, 8);
        box.setSurfaceBounds(320, 480, 512, 640);
        backend.removeChild(1, 2);
        destroy(2, 1);
        check(mount(3, VIEW_HSTACK) == box && box.getBackground() == null && box.getSurfaceHeightPx() == -1
            && box.getWindowOriginYQ4() == 0 && box.getLogicalBaseYQ4() == 0, "reset chrome and surface overrides");
        destroy(3);
    }

    private static NodeRecord addImage(FrameLayout group, IdentityHashMap<View, NodeRecord> index, boolean icon) {
        ImageView view = new ImageView(group.getContext());
        NodeRecord rec = new NodeRecord(view, VIEW_IMAGE);
        rec.isIcon = icon;
        index.put(view, rec);
        group.addView(view);
        return rec;
    }

    /** The image tint must be `want`, flagged dirty unless null. */
    private static void checkTint(NodeRecord rec, ColorStateList want, String message) {
        check(((ImageView) rec.view).getImageTintList() == want
            && (rec.dirtyFlags & AndroidViewTypes.DIRTY_IMAGE_TINT) != 0 == (want != null), message);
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
        checkTint(plain, AndroidViewTypes.M3_TINT_LIGHT, "chrome tints icon");
        checkTint(authored, AndroidViewTypes.M3_TINT_LIGHT, "chrome overrides icon tint");
        checkTint(photo, null, "skip photo");
        check(untracked.getImageTintList() == AndroidViewTypes.M3_TINT_LIGHT, "tint untracked");

        AndroidViewChromeStyle.clearM3ChildTints(group, map);
        checkTint(plain, null, "clear icon");
        ColorStateList own = ((ImageView) authored.view).getImageTintList();
        check(own != null && own.getDefaultColor() == 0xFF112233, "restore authored tint");
        checkTint(authored, own, "authored tint is flagged");
        checkTint(photo, null, "photo stays untinted");
        check(untracked.getImageTintList() == null, "clear untracked");

        backend.createView(410, VIEW_BOX);
        ImageView mountedIcon = (ImageView) mount(411, VIEW_IMAGE);
        backend.insertChild(410, 411, 0);
        batch(() -> {
            set(410, PROP_A11Y_ROLE, "chrome:chip_active");
            set(411, PROP_ASSET_ID, "icon:heart");
        });
        backend.onCommitPublished(1L, 0L, 1L);
        check(mountedIcon.getImageTintList() == AndroidViewTypes.M3_TINT_LIGHT, "tint icon assigned after active role");
        batch(() -> set(410, PROP_A11Y_ROLE, "chrome:chip"));
        backend.onCommitPublished(1L, 0L, 2L);
        check(mountedIcon.getImageTintList() == null, "inactive chip clears tint");
        backend.removeChild(410, 411);
        destroy(411, 410);
    }

    private View mount(int id, int kind, Object... change) {
        backend.createView(id, kind);
        set(id, change);
        return backend.getMountedView(id);
    }

    /** Set (property, value) pairs in order. */
    private void set(int id, Object... change) {
        for (int i = 0; i < change.length; i += 2) {
            if (change[i + 1] instanceof String) backend.setPropString(id, (int) change[i], (String) change[i + 1]);
            else backend.setPropInt(id, (int) change[i], (int) change[i + 1]);
        }
    }
    private void batch(Runnable changes) {
        backend.beginApplyBatch();
        changes.run();
        backend.endApplyBatch();
    }
    private void destroy(int... ids) { for (int id : ids) backend.destroyView(id); }
    private boolean isAt(View v, int x, int y, int w, int h) {
        return v.getLeft() == backend.q4ToPx(x) && v.getTop() == backend.q4ToPx(y)
            && v.getWidth() == backend.q4ToPx(w) && v.getHeight() == backend.q4ToPx(h);
    }
    private static void checkOutline(View v, ViewOutlineProvider provider, boolean clip, String message) {
        check(v.getOutlineProvider() == provider && v.getClipToOutline() == clip, message);
    }
    private static int fill(View v) { return ((ColorDrawable) v.getBackground()).getColor(); }

    private void testBackgroundPoolingAndBatching() {
        View box = mount(500, VIEW_BOX, PROP_BG_RGBA, 0x112233ff);
        check(fill(box) == 0xFF112233, "solid background fast path");
        set(500, PROP_RADIUS_Q4, 128);
        Drawable grad1 = box.getBackground();
        check(grad1 instanceof GradientDrawable, "rounded background");
        set(500, PROP_RADIUS_Q4, 0);
        check(box.getBackground() instanceof ColorDrawable, "clear radius");
        destroy(500);

        check(mount(501, VIEW_BOX, PROP_BG_RGBA, 0x445566ff, PROP_RADIUS_Q4, 64).getBackground() == grad1,
            "reuse gradient");
        destroy(501);

        View img1 = mount(502, VIEW_IMAGE, PROP_RADIUS_Q4, 96);
        ViewOutlineProvider op1 = img1.getOutlineProvider();
        check(op1 instanceof RoundRectOutlineProvider, "round image");
        set(502, PROP_RADIUS_Q4, 0);
        checkOutline(img1, ViewOutlineProvider.BACKGROUND, false, "clear image radius without fill");
        View img2 = mount(503, VIEW_IMAGE, PROP_RADIUS_Q4, 160);
        checkOutline(img2, op1, true, "reuse rounded outline");
        set(503, PROP_BG_RGBA, 0x112233ff);
        backend.unsetProp(503, PROP_RADIUS_Q4);
        checkOutline(img2, ViewOutlineProvider.BACKGROUND, false, "clear image radius with fill");
        destroy(502, 503);

        View cardBox = mount(511, VIEW_BOX);
        batch(() -> set(511, PROP_A11Y_ROLE, "chrome:card", PROP_CLIP, 1));
        check(cardBox.getOutlineProvider() instanceof RoundRectOutlineProvider && cardBox.getClipToOutline(),
            "round card");
        set(511, PROP_A11Y_ROLE, "");
        checkOutline(cardBox, ViewOutlineProvider.BOUNDS, true, "card removal restores bounds clip");
        destroy(511);

        View batched = mount(504, VIEW_BOX);
        backend.beginApplyBatch();
        set(504, PROP_BG_RGBA, 0xabcdefFF, PROP_RADIUS_Q4, 128, PROP_BORDER_W_Q4, 16, PROP_BORDER_RGBA, 0x102030ff);
        check(batched.getBackground() == null, "defer fill");
        backend.endApplyBatch();
        check(batched.getBackground() instanceof GradientDrawable, "flush fill");
        destroy(504);

        View aborted = mount(508, VIEW_BOX);
        backend.beginApplyBatch();
        set(508, PROP_BG_RGBA, 0x224466ff);
        backend.onCandidateAborted();
        check(fill(aborted) == 0xFF224466, "abort flushes fill");
        set(508, PROP_BG_RGBA, 0x224466ff);
        check(fill(aborted) == 0xFF224466, "repeat fill after abort");
        destroy(508);

        backend.createView(509, VIEW_BOX);
        View navView = mount(510, VIEW_BOX);
        batch(() -> {
            set(509, PROP_A11Y_ROLE, "chrome:root", PROP_BG_RGBA, 0xffffffff);
            set(510, PROP_A11Y_ROLE, "chrome:nav");
        });
        check(fill(navView) != 0xFF141218, "light nav");
        batch(() -> set(509, PROP_BG_RGBA, 0x000000ff));
        check(fill(navView) == 0xFF141218, "theme flip recolors nav");
        destroy(510, 509);

        View clippedBox = mount(507, VIEW_BOX);
        batch(() -> set(507, PROP_RADIUS_Q4, 96, PROP_CLIP, 1, PROP_BORDER_W_Q4, 16));
        check(clippedBox.getClipToOutline() && clippedBox.getOutlineProvider() instanceof RoundRectOutlineProvider
            && clippedBox.getForeground() instanceof GradientDrawable,
            "rounded clip with foreground stroke");
        destroy(507);

        AlienLayoutViewGroup parent = (AlienLayoutViewGroup) mount(505, VIEW_BOX);
        View child = mount(506, VIEW_SPACER);
        backend.insertChild(505, 506, 0);
        backend.setFrame(506, 16, 32, 160, 80);
        int exact = View.MeasureSpec.makeMeasureSpec(1000, View.MeasureSpec.EXACTLY);
        parent.measure(exact, exact);
        parent.layout(0, 0, 1000, 1000);
        android.view.ViewGroup.LayoutParams lp1 = child.getLayoutParams();
        check(lp1 instanceof AlienLayoutViewGroup.AlienLayoutParams, "child gets AlienLayoutParams");
        backend.setFrame(506, 48, 64, 160, 80);
        check(child.getLayoutParams() == lp1 && isAt(child, 48, 64, 160, 80), "move without resize");
        backend.setFrame(506, 64, 80, 320, 120);
        check(child.getLayoutParams() == lp1 && child.isLayoutRequested(), "in-place resize requests layout");
        parent.measure(exact, exact);
        parent.layout(0, 0, 1000, 1000);
        check(isAt(child, 64, 80, 320, 120) && child.getMeasuredWidth() == backend.q4ToPx(320)
            && child.getMeasuredHeight() == backend.q4ToPx(120), "resize measures and lays out exact bounds");
        backend.removeChild(505, 506);
        destroy(506, 505);
    }

    private void testMeasureCache(Context context) {
        // "Aa" and "BB" have the same Java String hash but different glyph widths.
        MeasuredSize a = backend.measureText(0, 400, 224, 0, 0, "Aa");
        MeasuredSize b = backend.measureText(0, 400, 224, 0, 0, "BB");
        check(a != b && a == backend.measureText(0, 400, 224, 0, 0, new String("Aa"))
            && b == backend.measureText(0, 400, 224, 0, 0, "BB"), "cache compares text, not hash alone");
        for (int[] k : new int[][]{{1, 400, 224, 0, 0}, {0, 600, 224, 0, 0}, {0, 400, 225, 0, 0},
                {0, 400, (1 << 30) | 224, 0, 0}, {0, 400, 224, 1, 0}, {0, 400, 224, 0, 1}}) {
            check(a != backend.measureText(k[0], k[1], k[2], k[3], k[4], "Aa"), "all measurement inputs key the cache");
        }
        check(TextMeasureCache.isSimpleSingleLineLtr("3m \u00B7 42 likes \u2014 caf\u00E9\u2026"),
            "fast-measure admits Latin-1 / General Punctuation metadata rows");
        check(!TextMeasureCache.isSimpleSingleLineLtr("line1\nline2")
            && !TextMeasureCache.isSimpleSingleLineLtr("a\u2028b"),
            "fast-measure rejects line breaks");
        check(backend.refreshConfiguration(context.getResources().getConfiguration()), "restore configuration");
        check(a != backend.measureText(0, 400, 224, 0, 0, "Aa"), "invalidate cached sizes after configuration change");
    }

    private void startCallbacksThenRecycle() {
        backend.setProfile(PROFILE_WAVE3_V1);
        backend.setTapListener((node, handler, epoch) -> taps++);
        backend.setLongPressListener((node, handler, epoch) -> longPresses++);
        View old = mount(1, VIEW_SPACER);
        String unused = state(old);
        set(1, PROP_A11Y_LABEL, "old label");
        backend.bindEvent(1, EV_TAP, 7, 1);
        backend.bindEvent(1, EV_LONG_PRESS, 9, 1);
        long now = SystemClock.uptimeMillis();
        MotionEvent down = MotionEvent.obtain(now, now, MotionEvent.ACTION_DOWN, 1f, 1f, 0);
        old.dispatchTouchEvent(down);
        down.recycle();
        backend.setFrame(1, 0, 0, 320, 160);
        set(1, PROP_ANIM_DURATION_MS, 300, PROP_TRANSLATE_X_Q4, 160);
        for (int alpha : new int[]{128, 255, 96}) set(1, PROP_OPACITY_Q8, alpha);
        set(1, PROP_A11Y_TRAITS, A11Y_TRAIT_HIDDEN);
        check(old.getContentDescription() == null && old.getAccessibilityDelegate() == null,
            "hiding clears the old accessibility metadata immediately");
        destroy(1);
        reused = mount(1, VIEW_SPACER);
        check(reused == old && !reused.performClick() && state(reused).equals(unused),
            "old gestures and TalkBack state do not follow the view");
        // Rebind the same ID so a stale runnable would have a live handler to target.
        backend.bindEvent(1, EV_LONG_PRESS, 11, 2);
    }

    private static void check(boolean condition, String message) {
        if (!condition) throw new AssertionError(message);
    }
}
