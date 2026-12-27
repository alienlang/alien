package com.alien.touch.sdk;

import android.animation.Animator;
import android.animation.AnimatorListenerAdapter;
import android.animation.ObjectAnimator;
import android.animation.PropertyValuesHolder;
import android.animation.ValueAnimator;
import android.content.Context;
import android.content.res.ColorStateList;
import android.graphics.Color;
import android.graphics.drawable.ColorDrawable;
import android.graphics.drawable.GradientDrawable;
import android.os.Build;
import android.os.Handler;
import android.provider.Settings;
import android.view.Gravity;
import android.view.MotionEvent;
import android.view.View;
import android.view.ViewGroup;
import android.view.ViewOutlineProvider;
import android.view.accessibility.AccessibilityNodeInfo;
import android.widget.EditText;
import android.widget.FrameLayout;
import android.widget.ImageView;
import android.widget.ProgressBar;
import android.widget.TextView;

import com.alien.touch.AlienAccessibility;
import com.alien.touch.AlienGestureClassifier;
import com.alien.touch.AlienViewBackend;
import com.alien.touch.AmProtocol;
import com.alien.touch.sdk.AndroidViewTypes.NodeRecord;
import com.alien.touch.sdk.AndroidViewTypes.PooledButton;
import com.alien.touch.sdk.AndroidViewTypes.PooledTextView;
import com.alien.touch.sdk.AndroidViewTypes.RoundRectOutlineProvider;
import com.alien.touch.sdk.AndroidViewTypes.TextFieldState;
import com.alien.touch.sdk.AndroidViewTypes.ViewPool;

import java.util.IdentityHashMap;

import static com.alien.touch.sdk.AlienLayoutViewGroup.refreshRoundedClips;
import static com.alien.touch.sdk.TextMeasureCache.B_LONG_PRESS;
import static com.alien.touch.sdk.TextMeasureCache.B_REFRESH;
import static com.alien.touch.sdk.TextMeasureCache.B_SWIPE;
import static java.lang.Float.floatToRawIntBits;
import static java.lang.Float.intBitsToFloat;

/**
 * Material 3 chrome styling, background/clip, compositor transforms, accessibility and Wave 3 gestures for
 * AndroidViewBackend. Token tables, ownership rules, bg/clip planning, transform coalescing and spring/ease curves
 * run in Typed Alien-S (`am_sdk_leaf_s.aln`) for all 11 supported chrome:* roles.
 */
final class AndroidViewChromeStyle {

    private AndroidViewChromeStyle() {}

    /** Tint (mode 0: M3 color + tintList), restore (1: the record's fg, else black, and a null tint) or apply the app
     * fg (2) to one view; am_sdk_s_m3_tint_plan picks the setters from mode | b2 TextView, b3 ImageView, b4
     * PooledTextView, b5 PooledButton, b6 record, b7 icon, b8 app fg, b9 color filter, b10 tint == tintList, b11 M3
     * tint, b12 tint == plain fg. */
    static void m3ViewColor(View c, NodeRecord r, int color, ColorStateList tintList, int mode,
                            NodeRecord owner, long seq, AndroidViewBackend host, long theme, boolean publish) {
        ImageView iv = (c instanceof ImageView) ? (ImageView) c : null;
        ColorStateList cur = (iv != null) ? iv.getImageTintList() : null;
        int fg = (mode != 1) ? color : (r != null && r.hasFgColor) ? r.fgColorArgb : Color.BLACK;
        int in = mode | (c instanceof TextView ? 4 : 0) | (iv != null ? 8 : 0)
            | (c instanceof PooledTextView ? 16 : 0) | (c instanceof PooledButton ? 32 : 0) | (r != null ? 64 : 0)
            | (r != null && r.isIcon ? 128 : 0) | (r != null && r.hasFgColor ? 256 : 0)
            | (iv != null && iv.getColorFilter() != null ? 512 : 0);
        int act = m3Plan(in, cur, tintList, fg);
        /* Plain color getters may reenter: run them before the check (act 16 -> 32 or none). */
        if ((act & 16) != 0 && (in & 48) == 0) act ^= AndroidViewTypes.showsColor((TextView) c, fg) ? 16 : 48;
        if (superseded(owner, seq, host, theme, publish)) return;
        if ((act & 1) != 0) {
            /* The tint is read after clearColorFilter (a custom ImageView may reset it there): re-plan if it moved. */
            iv.clearColorFilter();
            if (iv.getImageTintList() != cur) act = m3Plan(in, iv.getImageTintList(), tintList, fg) & ~1;
            if (superseded(owner, seq, host, theme, publish)) return;
        }
        if ((act & 2) != 0) {
            ColorStateList t = ((act & 4) != 0) ? ColorStateList.valueOf(fg) : tintList;
            if (r != null) AndroidViewTypes.setNodeImageTint(r, t);
            else iv.setImageTintList(t);
        }
        if ((act & 8) != 0) ((PooledButton) c).resetDefaultColor();
        if ((act & 16) != 0) AndroidViewTypes.applyTypo(c, 12, fg, 0f);
        if ((act & 32) != 0) ((TextView) c).setTextColor(fg);
    }

    /** am_sdk_s_m3_tint_plan over the view facts `in` plus the tint facts of `cur` (b10..b12). */
    private static int m3Plan(int in, ColorStateList cur, ColorStateList tintList, int fg) {
        return (int) TextMeasureCache.scalarOp(1, in | (cur == tintList ? 1024 : 0)
            | (cur == AndroidViewTypes.M3_TINT_DARK || cur == AndroidViewTypes.M3_TINT_LIGHT ? 2048 : 0)
            | (cur != null && !cur.isStateful() && cur.getDefaultColor() == fg ? 4096 : 0), 0, 0, 0, 0);
    }

    /** A callback gave the owner a newer role or, in tint walks, a newer theme or an open publish batch. */
    private static boolean superseded(NodeRecord owner, long seq, AndroidViewBackend host, long theme,
                                      boolean publish) {
        return (owner != null && owner.roleSeq != seq)
            || (host != null && (host.themeSeq != theme || publish && host.applyBatchDepth > 0));
    }

    /** Modes: 0 publish, 1 restore root, 2 restore child. Actions: 0 prune, 1 tint snapshot, 2 restore live. */
    static int walkPlan(int mode, int role) {
        long plan = TextMeasureCache.scalarOp(6, 10, mode, role, 0, 0);
        if (plan != (mode == 0 ? 257 : 258) && (plan != 256 || mode == 1)) {
            throw new UnsatisfiedLinkError("Invalid SDK chrome walk");
        }
        return (int) plan - 256;
    }

    /** Restore the app-authored fgColorArgb (or default), skipping surviving nested tinted chrome. */
    static void clearM3ChildTints(View v, IdentityHashMap<View, NodeRecord> index) {
        walkChrome(v, 0, null, index, null, walkPlan(1, 0), null, 0L, null, 0L, false);
    }

    /** Inherit the plan through plain children; restores replan. Stops once superseded. */
    static void walkChrome(View v, int color, ColorStateList tint, IdentityHashMap<View, NodeRecord> index,
                           IdentityHashMap<View, Boolean> visited, int action, NodeRecord owner, long seq,
                           AndroidViewBackend host, long theme, boolean publish) {
        if (action == 0 || v == null || superseded(owner, seq, host, theme, publish)
                || (visited != null && visited.put(v, Boolean.TRUE) != null)) {
            return;
        }
        if (v instanceof TextView || v instanceof ImageView) {
            m3ViewColor(v, index == null ? null : index.get(v), color, tint, action - 1, owner, seq, host, theme,
                publish);
        } else if (v instanceof ViewGroup) {
            ViewGroup group = (ViewGroup) v;
            int limit = action == 1 ? group.getChildCount() : -1;
            for (int i = 0; i < (limit < 0 ? group.getChildCount() : limit)
                    && !superseded(owner, seq, host, theme, publish); i++) {
                View child = group.getChildAt(i);
                NodeRecord rec = action == 2 ? (index == null ? null : index.get(child)) : null;
                int next = rec == null || rec.chromeRoleId() == 0 ? action : walkPlan(2, rec.chromeRoleId());
                walkChrome(child, color, tint, index, visited, next, owner, seq, host, theme, publish);
            }
        }
    }

    static void restoreAppChromeProps(NodeRecord rec, int oldId) {
        if ((TextMeasureCache.chromeApply(rec.state, -1, oldId, 0f, new long[3]) & 16) == 0) return;
        View v = rec.view;
        boolean appZ = rec.hasFlag(TextMeasureCache.NF_HAS_APP_Z);
        v.setElevation(v instanceof PooledButton ? ((PooledButton) v).defaultElevation : 0f);
        if (appZ) v.setZ((float) rec.state[TextMeasureCache.NS_APP_Z]);
        updateZDirty(rec);
    }

    /** Apply M3 chrome role styling via Typed Alien-S (8dp/16dp radii and 1dp/0.75dp outlines are derived from
     * density in float32/float64 math inside the leaf); returns true when background/clip needs flushing. */
    static boolean applyChromeRole(NodeRecord rec, int roleId, boolean isDarkSurface, long lightPlan, long darkPlan,
                                   float density, AndroidViewBackend host,
                                   IdentityHashMap<View, NodeRecord> viewIndex,
                                   IdentityHashMap<View, Boolean> visited) {
        long[] out = new long[3];
        int act = TextMeasureCache.chromeApply(rec.state, roleId, isDarkSurface ? 1 : 0, density, out);
        if ((act & 2) != 0) {
            host.applyThemePlan(out[2] != 0L, out[2] != 0L ? darkPlan : lightPlan);
        }
        if ((act & 4) != 0) {
            walkChrome(rec.view, (int) out[1], out[2] != 0L ? AndroidViewTypes.M3_TINT_DARK
                : AndroidViewTypes.M3_TINT_LIGHT, viewIndex, visited, 1, rec, rec.roleSeq, host, host.themeSeq, false);
        }
        if ((act & 8) != 0) {
            rec.view.setElevation((out[0] * 0.25f) * density);
            updateZDirty(rec);
        }
        return (act & 1) != 0;
    }

    static void updateZDirty(NodeRecord rec) {
        rec.setDirty(AndroidViewTypes.DIRTY_Z, AndroidViewTypes.zChanged(rec.view));
        refreshRoundedClips(rec.view);
    }

    static void applyRoundedClip(NodeRecord rec, ViewPool pool, boolean groupChanged) {
        View v = rec.view;
        ViewOutlineProvider old = v.getOutlineProvider();
        long[] out = rec.xformOut;
        int act = TextMeasureCache.bgClipPlan(rec.state, rec.dirtyFlags, 1 | (v instanceof ImageView ? 4 : 0)
            | (groupChanged ? 32 : 0) | (old instanceof RoundRectOutlineProvider ? 16 : 0), out);
        if (act != 0) {
            rec.dirtyFlags = (int) out[0];
            float radius = intBitsToFloat((int) out[1]);
            if (act == 1 && old instanceof RoundRectOutlineProvider) {
                ((RoundRectOutlineProvider) old).radius = radius;
                v.invalidateOutline();
            } else if (act != 4) {
                v.setOutlineProvider(act == 1 ? pool.obtainOutlineProvider(radius)
                    : act == 2 ? ViewOutlineProvider.BOUNDS : ViewOutlineProvider.BACKGROUND);
                if (old instanceof RoundRectOutlineProvider) pool.recycleOutlineProvider((RoundRectOutlineProvider) old);
            }
            v.setClipToOutline(act <= 2);
        }
        refreshRoundedClips(v);
    }

    // Android draws backgrounds before children and image content. Keep their stroke in a separate foreground.
    static void clearBorder(NodeRecord rec, ViewPool pool) {
        GradientDrawable old = rec.borderDrawable;
        if (old == null) return;
        rec.borderDrawable = null;
        if (rec.view.getForeground() == old) rec.view.setForeground(null);
        pool.recycleBgDrawable(old);
    }

    static void applyBackground(NodeRecord rec, ViewPool pool) {
        View v = rec.view;
        Object defBg = v instanceof PooledButton ? ((PooledButton) v).defaultBackground : null;
        int inFlags = (rec.bgDrawable != null ? 2 : 0) | (defBg != null ? 8 : 0)
            | (v instanceof AlienLayoutViewGroup ? 32 : 0);
        long[] out = rec.xformOut;
        int act = TextMeasureCache.bgClipPlan(rec.state, rec.dirtyFlags, inFlags, out);
        rec.dirtyFlags = (int) out[0];
        int bgColor = (int) out[1];
        float rad = Float.intBitsToFloat((int) out[2]);
        int bw = (int) out[3];
        int bc = (int) out[4];
        if (act != 0 && (act != 3 || bw == 0)) clearBorder(rec, pool);
        if (act == 1 || act == 2) {
            GradientDrawable old = rec.bgDrawable;
            rec.bgDrawable = null;
            /* Act 2 is the solid fast path (no radius or border): setBackgroundColor instead of GradientDrawable. */
            /* Never mutate a PooledButton's themed ColorDrawable defaultBackground in place. */
            if (act == 1 || (defBg instanceof ColorDrawable && v.getBackground() == defBg)) {
                v.setBackground(null);
            }
            if (act == 2) v.setBackgroundColor(bgColor);
            pool.recycleBgDrawable(old);
        } else if (act == 3) {
            boolean newlyBound = rec.bgDrawable == null;
            if (newlyBound) rec.bgDrawable = pool.obtainBgDrawable();
            GradientDrawable d = rec.bgDrawable;
            d.setColor(bgColor);
            d.setCornerRadius(rad);
            if (bw > 0 && (v instanceof ViewGroup || v instanceof ImageView)) {
                d.setStroke(0, 0);
                GradientDrawable edge = rec.borderDrawable;
                if (edge == null) edge = pool.obtainBgDrawable();
                edge.setColor(0);
                edge.setCornerRadius(rad);
                edge.setStroke(bw, bc);
                rec.borderDrawable = edge;
                if (v.getForeground() != edge) v.setForeground(edge);
            } else d.setStroke(bw, bc);
            if (newlyBound) v.setBackground(d);
            else v.invalidate();
        }
        applyRoundedClip(rec, pool, false);
    }

    static void applyEditTextValueSuppressed(EditText et, TextFieldState st, String target) {
        String current = et.getText().toString();
        if (target.equals(current)) {
            return;
        }
        long[] out = new long[2];
        /* planOp 3 runs the am_sdk_s_xform_op 1 selection clamp on a native scratch node (no Java node copy). */
        int atEnd = TextMeasureCache.planOp(3, 1, current.length(), et.getSelectionStart(), et.getSelectionEnd(),
            target.length(), 0L, 0L, 0L, 0L, out);
        final int ns = (int) out[0];
        final int ne = (int) out[1];
        final boolean prevSuppress = st.suppressCallback;
        st.suppressCallback = true;
        try {
            et.clearComposingText();
            et.setText(target);
            if (atEnd != 0) {
                et.setSelection(ns);
            } else {
                et.setSelection(ns, ne);
            }
        } finally {
            st.suppressCallback = prevSuppress;
        }
    }

    /** Stage one half of a programmatic (text, rev) pair (op 0 = rev, 1 = text staged in st.pendingText); once paired,
     * am_sdk_s_text_rev_op rejects a stale (<) or echo (==) rev and applies a newer one as the watermark. */
    static void stageTextPair(EditText et, TextFieldState st, int op, long rev) {
        int r = TextMeasureCache.textRevOp(st.rev, op, rev, 0L, 0L);
        if (r <= 0) return;
        String incomingText = st.pendingText;
        st.pendingText = null;
        if (r != 2) return;
        st.committedText = incomingText;
        applyEditTextValueSuppressed(et, st, incomingText);
    }

    static void cancelAlphaAnimation(NodeRecord rec) {
        if (rec.alphaEndAction != null) {
            rec.alphaEndAction = null;
            rec.view.animate().cancel();
        }
    }

    static void cancelTransformAnimation(NodeRecord rec) {
        if (rec.transformAnimator != null) {
            rec.transformAnimator.cancel();
            rec.transformAnimator = null;
        }
        rec.setFlag(TextMeasureCache.NF_HAS_ANIM_TARGET, false);
    }

    static boolean animatorsEnabled(View v) {
        return Build.VERSION.SDK_INT >= 26 ? ValueAnimator.areAnimatorsEnabled()
            : Settings.Global.getFloat(v.getContext().getContentResolver(), Settings.Global.ANIMATOR_DURATION_SCALE, 1f) != 0f;
    }

    /** Feedback and app transforms share cancellation and incarnation fences, independent of View.animate() alpha. */
    static void startFeedbackScale(NodeRecord rec, float fromScale, long durationMs) {
        if (!animatorsEnabled(rec.view)) return;
        cancelTransformAnimation(rec);
        runTransform(rec, fromScale, durationMs, null);
    }

    private static void runTransform(NodeRecord rec, float from, long duration, long[] init) {
        View v = rec.view;
        long inc = rec.incarnation;
        int curve = (int) rec.state[TextMeasureCache.NS_ANIM_CURVE];
        // Native writes only reach scratch, never the immutable starts and targets.
        long[] frame = init == null ? null : new long[13];
        ValueAnimator va = init == null ? ObjectAnimator.ofPropertyValuesHolder(v,
            PropertyValuesHolder.ofFloat(View.SCALE_X, 1f), PropertyValuesHolder.ofFloat(View.SCALE_Y, 1f))
            : ValueAnimator.ofFloat(0f, 1f);
        va.setDuration(duration);
        if (frame == null) {
            rec.dirtyFlags |= AndroidViewTypes.DIRTY_SCALE;
            AndroidViewTypes.setScale(v, from);
            refreshRoundedClips(v);
            va.setInterpolator(new android.view.animation.DecelerateInterpolator(1.6f));
        } else va.addUpdateListener(anim -> {
            if (rec.transformAnimator != anim || rec.incarnation != inc || rec.view != v) return;
            float u = (Float) anim.getAnimatedValue();
            System.arraycopy(init, 0, frame, 0, 8);
            frame[8] = floatToRawIntBits(v.getTranslationX());
            frame[9] = floatToRawIntBits(v.getTranslationY());
            frame[10] = floatToRawIntBits(v.getRotation());
            frame[11] = floatToRawIntBits(v.getScaleX());
            frame[12] = floatToRawIntBits(v.getScaleY());
            int m = TextMeasureCache.poolTypoOp(frame, 18, curve, floatToRawIntBits(u), rec.dirtyFlags);
            if ((m & ~0x3fffff) != 0x400000) throw new UnsatisfiedLinkError("Invalid SDK animation frame");
            float x = intBitsToFloat((int) frame[8]), y = intBitsToFloat((int) frame[9]);
            float r = intBitsToFloat((int) frame[10]), s = intBitsToFloat((int) frame[11]);
            setTransformValues(rec, m & 0x3fffff, x, y, r, s);
        });
        va.addListener(new AnimatorListenerAdapter() {
            @Override public void onAnimationCancel(Animator a) {
                if (frame == null && rec.transformAnimator == a) rec.transformAnimator = null;
            }
            @Override public void onAnimationEnd(Animator a) {
                if (rec.transformAnimator != a || rec.incarnation != inc || rec.view != v) return;
                rec.transformAnimator = null;
                if (frame != null) rec.setFlag(TextMeasureCache.NF_HAS_ANIM_TARGET, false);
                else {
                    rec.setDirty(AndroidViewTypes.DIRTY_SCALE, rec.state[TextMeasureCache.NS_SCALE_Q8] != 256L);
                    refreshRoundedClips(v);
                }
            }
        });
        rec.transformAnimator = va;
        va.start();
    }

    private static void setTransformValues(NodeRecord rec, int m, float tx, float ty, float rot, float sc) {
        View v = rec.view;
        if ((m & 1) != 0) v.setTranslationX(tx);
        if ((m & 2) != 0) v.setTranslationY(ty);
        if ((m & 4) != 0) v.setRotation(rot);
        if ((m & 8) != 0) AndroidViewTypes.setScale(v, sc);
        rec.dirtyFlags = m >>> 4;
        if ((m & 15) != 0) refreshRoundedClips(v);
    }

    static void applyCompositorTransform(final NodeRecord rec, float density) {
        final View v = rec.view;
        long[] xo = rec.xformOut;
        int inFlags = (rec.transformAnimator != null ? 1 : 0)
            | (animatorsEnabled(v) ? 2 : 0)
            | (rec.dirtyFlags << 4);
        // One call plans targets [0..3], lazy pivot [4..5], setters and dirty bits, without allocating.
        int act = TextMeasureCache.compositorPlan(rec.state, density, v.getTranslationX(), v.getTranslationY(),
            v.getRotation(), v.getScaleX(), v.getScaleY(), inFlags, xo);
        // Snapshot: setters and cancel callbacks may reenter.
        float tx = intBitsToFloat((int) xo[0]), ty = intBitsToFloat((int) xo[1]);
        float rot = intBitsToFloat((int) xo[2]), sc = intBitsToFloat((int) xo[3]);
        if ((act & 1) != 0) {
            v.setPivotX(xo[4] * 0.5f);
            v.setPivotY(xo[5] * 0.5f);
            rec.dirtyFlags |= AndroidViewTypes.DIRTY_PIVOT;
        }
        if ((act & 2) != 0) cancelTransformAnimation(rec);
        if ((act & 4) != 0) setTransformValues(rec, act >>> 4, tx, ty, rot, sc);
        if ((act & 8) == 0) return;
        rec.setFlag(TextMeasureCache.NF_HAS_ANIM_TARGET, true);
        // Immutable starts [0..3] and targets [4..7].
        long[] init = {floatToRawIntBits(v.getTranslationX()), floatToRawIntBits(v.getTranslationY()),
            floatToRawIntBits(v.getRotation()), floatToRawIntBits(v.getScaleX()), floatToRawIntBits(tx),
            floatToRawIntBits(ty), floatToRawIntBits(rot), floatToRawIntBits(sc)};
        runTransform(rec, 0f, (int) rec.state[TextMeasureCache.NS_ANIM_DUR], init);
    }

    static void applyWave3Accessibility(int profile, NodeRecord rec) {
        if (profile != AmProtocol.PROFILE_WAVE3_V1 || rec == null) return;
        final AlienAccessibility.Semantics sem = AlienAccessibility.resolve(
            rec.kind, rec.a11yLabel, rec.a11yRole,
            (int) rec.state[TextMeasureCache.NS_A11Y_TRAITS],
            rec.hasFlag(TextMeasureCache.NF_ENABLED));
        View target = AndroidViewTypes.semanticView(rec);
        if (sem.hidden) {
            clearSemantics(rec.view);
            if (rec.scrollView != null) {
                clearSemantics(rec.scrollView);
                rec.scrollView.setImportantForAccessibility(View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS);
            }
            /* Hide the entire host (scroll container, overlay spinner, and descendants) in one step. */
            rec.view.setImportantForAccessibility(View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS);
            rec.setDirty(AndroidViewTypes.DIRTY_DESCRIPTION | AndroidViewTypes.DIRTY_A11Y_DELEGATE, false);
            rec.dirtyFlags |= AndroidViewTypes.DIRTY_A11Y_IMPORTANCE;
            return;
        }
        if (rec.scrollView != null) {
            /* Keep the FrameLayout overlay host transparent so TalkBack binds label/role to AlienScrollView. */
            clearSemantics(rec.view);
            rec.view.setImportantForAccessibility(View.IMPORTANT_FOR_ACCESSIBILITY_NO);
        }
        boolean stop = AlienAccessibility.isAccessibilityStop(
            rec.kind, sem,
            rec.hasFlag(TextMeasureCache.NF_HAS_BOUND_TAP),
            rec.hasFlag(TextMeasureCache.NF_HAS_BOUND_TOGGLE));
        target.setImportantForAccessibility(stop
            ? View.IMPORTANT_FOR_ACCESSIBILITY_YES
            : View.IMPORTANT_FOR_ACCESSIBILITY_NO);
        target.setContentDescription(sem.name);
        rec.setDirty(AndroidViewTypes.DIRTY_DESCRIPTION, sem.name != null);
        rec.dirtyFlags |= AndroidViewTypes.DIRTY_A11Y_IMPORTANCE | AndroidViewTypes.DIRTY_A11Y_DELEGATE;
        final String className = AlienAccessibility.androidClassNameFor(sem.role);
        target.setAccessibilityDelegate(new View.AccessibilityDelegate() {
            @Override
            public void onInitializeAccessibilityNodeInfo(View host, AccessibilityNodeInfo info) {
                super.onInitializeAccessibilityNodeInfo(host, info);
                if (sem.name != null) info.setContentDescription(sem.name);
                if (className != null) info.setClassName(className);
                info.setHeading(sem.heading);
                info.setSelected(sem.selected);
                info.setEnabled(sem.enabled);
            }
        });
    }

    private static void clearSemantics(View v) {
        v.setContentDescription(null);
        v.setAccessibilityDelegate(null);
    }

    static void cancelLongPress(Handler uiHandler, NodeRecord rec) {
        if (rec.pendingLongPressRunnable != null) {
            uiHandler.removeCallbacks(rec.pendingLongPressRunnable);
            rec.pendingLongPressRunnable = null;
        }
    }

    /** needTouch = a LONG_PRESS / SWIPE / REFRESH handler is bound; the FSM and classifier run in Typed Alien-S. */
    static void updateWave3GestureTouchListener(final long id, final NodeRecord rec, boolean needTouch,
                                                final AndroidViewBackend host) {
        final Handler uiHandler = host.uiHandler();
        cancelLongPress(uiHandler, rec);
        View touchTarget = AndroidViewTypes.semanticView(rec);
        if (!needTouch) {
            if (rec.gestureListener != null) {
                rec.gestureListener = null;
                touchTarget.setOnTouchListener(null);
            }
            return;
        }
        final long[] g = rec.binds;
        final long[] out = new long[4];
        rec.gestureListener = new View.OnTouchListener() {
            @Override public boolean onTouch(View v, MotionEvent ev) {
                // A listener retained across unbind/destroy must not observe a reused record.
                if (rec.gestureListener != this) return false;
                AndroidViewTypes.AlienScrollView sv = rec.scrollView;
                long facts = (long) floatToRawIntBits(host.getDensity()) << 32 | (long) ev.getPointerId(0) << 16
                    | ev.getActionMasked() << 8 | 128 | (g[0] >= 0 && ev.findPointerIndex((int) g[0]) >= 0 ? 1 : 0)
                    | (rec.hasFlag(TextMeasureCache.NF_ENABLED) ? 2 : 0) | (sv != null ? 4 : 0)
                    | (rec.hasFlag(TextMeasureCache.NF_REFRESHING) ? 8 : 0) | (id != 0 ? 16 : 0);
                long sy = sv == null ? 0 : sv.ss[TextMeasureCache.SS_COMMITTED_Y];
                int act = TextMeasureCache.gestureOp(g, 7, ev.getEventTime(), floatToRawIntBits(ev.getRawX()),
                    floatToRawIntBits(ev.getRawY()), facts, sy, out) - 256;
                if (act < 0 || act > 25) throw new UnsatisfiedLinkError("Invalid SDK motion plan");
                if (act != 0) cancelLongPress(uiHandler, rec);
                if (act == 3) {
                    rec.pendingLongPressRunnable = new Runnable() {
                        @Override public void run() {
                            if (rec.pendingLongPressRunnable != this) return;
                            AlienViewBackend.LongPressListener lp = host.longPressListener();
                            if (lp == null || host.node(id) != rec) {
                                rec.pendingLongPressRunnable = null;
                                return;
                            }
                            int fire = TextMeasureCache.gestureOp(g, 8, 0, 0, 0, 0, 0, null);
                            if ((fire & ~1) != 256) throw new UnsatisfiedLinkError("Invalid SDK timer plan");
                            rec.pendingLongPressRunnable = null;
                            if (fire == 257) lp.onLongPress(id, g[B_LONG_PRESS], g[B_LONG_PRESS + 1]);
                        }
                    };
                    uiHandler.postDelayed(rec.pendingLongPressRunnable, AlienGestureClassifier.LONG_PRESS_MIN_MS);
                } else if (act == 9 && host.longPressListener() != null) {
                    host.longPressListener().onLongPress(id, g[B_LONG_PRESS], g[B_LONG_PRESS + 1]);
                    return true;
                } else if (act == 17 && host.swipeListener() != null) {
                    host.swipeListener().onSwipe(id, g[B_SWIPE], (int) out[0], (int) out[1], (int) out[2],
                        (int) out[3], g[B_SWIPE + 1]);
                    return true;
                } else if (act == 25 && host.refreshListener() != null) {
                    host.refreshListener().onRefresh(id, g[B_REFRESH], (int) out[1], g[B_REFRESH + 1]);
                    return true;
                }
                return act == 5;
            }
        };
        touchTarget.setOnTouchListener(rec.gestureListener);
    }

    static void updateRefreshSpinner(Context context, NodeRecord rec, int spinnerSizePx) {
        if (rec == null || rec.scrollView == null || !(rec.view instanceof FrameLayout)) return;
        FrameLayout host = (FrameLayout) rec.view;
        if (rec.hasFlag(TextMeasureCache.NF_REFRESHING)) {
            if (rec.refreshSpinner == null) {
                ProgressBar pb = new ProgressBar(context);
                pb.setIndeterminate(true);
                FrameLayout.LayoutParams lp = new FrameLayout.LayoutParams(spinnerSizePx, spinnerSizePx,
                    Gravity.TOP | Gravity.CENTER_HORIZONTAL);
                host.addView(pb, lp);
                rec.refreshSpinner = pb;
            }
            rec.refreshSpinner.setVisibility(View.VISIBLE);
        } else if (rec.refreshSpinner != null) {
            rec.refreshSpinner.setVisibility(View.GONE);
        }
    }
}
